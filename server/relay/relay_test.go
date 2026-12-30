package main

import (
	"context"
	"encoding/binary"
	"encoding/json"
	"errors"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/coder/websocket"
)

type peer struct {
	t    *testing.T
	conn *websocket.Conn
}

func start(t *testing.T, change func(*config)) (*server, string) {
	t.Helper()
	cfg := defaults
	if change != nil {
		change(&cfg)
	}
	s := newServer(cfg)
	ts := httptest.NewServer(s.handler())
	t.Cleanup(ts.Close)
	return s, "ws" + strings.TrimPrefix(ts.URL, "http") + "/ws"
}

func dial(t *testing.T, url, room, sim string) *peer {
	t.Helper()
	conn, _, err := websocket.Dial(context.Background(), url, nil)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { conn.CloseNow() })
	p := &peer{t, conn}
	p.json(map[string]any{"t": "hello", "v": protocolVersion, "sim": sim, "room": room, "name": "Test"})
	return p
}

func (p *peer) json(v any) {
	p.t.Helper()
	data, _ := json.Marshal(v)
	if err := p.conn.Write(context.Background(), websocket.MessageText, data); err != nil {
		p.t.Fatal(err)
	}
}

func (p *peer) input(tick uint32, count byte, body string) {
	p.t.Helper()
	data := append(binary.BigEndian.AppendUint32(nil, tick), count)
	if err := p.conn.Write(context.Background(), websocket.MessageBinary, append(data, body...)); err != nil {
		p.t.Fatal(err)
	}
}

func (p *peer) read() (websocket.MessageType, []byte, error) {
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	return p.conn.Read(ctx)
}

func (p *peer) expect(kind string) map[string]any {
	p.t.Helper()
	mt, data, err := p.read()
	if err != nil {
		p.t.Fatalf("waiting for %s: %v", kind, err)
	}
	var m map[string]any
	if mt != websocket.MessageText || json.Unmarshal(data, &m) != nil || m["t"] != kind {
		p.t.Fatalf("want %s, got %q", kind, data)
	}
	return m
}

func (p *peer) expectInput(slot byte, tick uint32, body string) {
	p.t.Helper()
	mt, data, err := p.read()
	if err != nil || mt != websocket.MessageBinary {
		p.t.Fatalf("want input, got %v %q %v", mt, data, err)
	}
	if data[0] != slot || binary.BigEndian.Uint32(data[1:]) != tick || string(data[6:]) != body {
		p.t.Fatalf("want slot %d tick %d %q, got % x", slot, tick, body, data)
	}
}

func (p *peer) expectRefused(reason error) {
	p.t.Helper()
	for {
		_, _, err := p.read()
		if err == nil {
			continue
		}
		var ce websocket.CloseError
		if !errors.As(err, &ce) || ce.Reason != reason.Error() {
			p.t.Fatalf("want close %q, got %v", reason, err)
		}
		return
	}
}

// pair opens a room with two players and starts the game.
func pair(t *testing.T, url string) (a, b *peer) {
	t.Helper()
	a = dial(t, url, "", "s1")
	code := a.expect("room")["code"].(string)
	b = dial(t, url, strings.ToLower(code), "s1")
	if m := b.expect("room"); m["you"].(float64) != 1 || m["host"].(float64) != 0 || len(m["players"].([]any)) != 2 {
		t.Fatalf("lobby: %v", m)
	}
	a.expect("room")
	a.json(map[string]any{"t": "start", "data": map[string]any{"seed": 7}})
	for _, p := range []*peer{a, b} {
		if m := p.expect("start"); m["data"].(map[string]any)["seed"].(float64) != 7 {
			t.Fatalf("start: %v", m)
		}
	}
	return a, b
}

func TestInputReachesTheOtherPlayerInOrder(t *testing.T) {
	_, url := start(t, nil)
	a, b := pair(t, url)
	a.input(0, 3, "abc")
	a.input(3, 3, "def")
	b.expectInput(0, 0, "abc")
	b.expectInput(0, 3, "def")
	b.input(0, 1, "x")
	a.expectInput(1, 0, "x")
	a.json(map[string]any{"t": "hash", "tick": 60, "fp": 4294967295})
	if m := b.expect("hash"); m["slot"].(float64) != 0 || m["fp"].(float64) != 4294967295 {
		t.Fatalf("hash: %v", m)
	}
}

func TestLeavingNamesTheFirstMissingTick(t *testing.T) {
	_, url := start(t, nil)
	a, b := pair(t, url)
	a.input(0, 3, "abc")
	a.input(3, 2, "de")
	a.conn.CloseNow()
	b.expectInput(0, 0, "abc")
	b.expectInput(0, 3, "de")
	if m := b.expect("left"); m["slot"].(float64) != 0 || m["tick"].(float64) != 5 || m["host"].(float64) != 1 {
		t.Fatalf("left: %v", m)
	}
}

func TestSkippedTickIsRefused(t *testing.T) {
	_, url := start(t, nil)
	a, _ := pair(t, url)
	a.input(1, 1, "a")
	a.expectRefused(errBad)
}

func TestRefusals(t *testing.T) {
	_, url := start(t, nil)
	dial(t, url, "ZZZZZ", "s1").expectRefused(errNotFound)

	a := dial(t, url, "", "s1")
	code := a.expect("room")["code"].(string)
	dial(t, url, code, "s2").expectRefused(errVersion)
	for i := 1; i < maxPlayers; i++ {
		dial(t, url, code, "s1").expect("room")
	}
	dial(t, url, code, "s1").expectRefused(errFull)
}

func TestRunningGameTakesNobodyIn(t *testing.T) {
	s, url := start(t, nil)
	pair(t, url)
	s.hub.mu.Lock()
	var code string
	for code = range s.hub.rooms {
	}
	s.hub.mu.Unlock()
	dial(t, url, code, "s1").expectRefused(errRunning)
}

func TestHostSeatMovesOnAndLoneHostCannotStart(t *testing.T) {
	_, url := start(t, nil)
	a := dial(t, url, "", "s1")
	code := a.expect("room")["code"].(string)
	b := dial(t, url, code, "s1")
	b.expect("room")
	a.conn.CloseNow()
	if m := b.expect("room"); m["host"].(float64) != 1 || len(m["players"].([]any)) != 1 {
		t.Fatalf("after host left: %v", m)
	}
	b.json(map[string]any{"t": "start"})
	b.json(map[string]any{"t": "ping", "ts": 5, "rtt": 40})
	if m := b.expect("pong"); m["ts"].(float64) != 5 {
		t.Fatalf("pong: %v", m)
	}
}

func TestStartCarriesTheMeasuredDelays(t *testing.T) {
	_, url := start(t, nil)
	a := dial(t, url, "", "s1")
	code := a.expect("room")["code"].(string)
	b := dial(t, url, code, "s1")
	b.expect("room")
	a.expect("room")
	b.json(map[string]any{"t": "ping", "rtt": 80})
	b.expect("pong")
	a.json(map[string]any{"t": "start"})
	players := a.expect("start")["players"].([]any)
	if got := players[1].(map[string]any)["rtt"].(float64); got != 80 {
		t.Fatalf("rtt %v", got)
	}
}

func TestSlowLoadingIsNoSilence(t *testing.T) {
	s, url := start(t, func(c *config) { c.silence = 100 * time.Millisecond })
	a, b := pair(t, url)
	time.Sleep(400 * time.Millisecond)
	a.input(0, 1, "a")
	b.expectInput(0, 0, "a")
	if s.hub.count() != 1 {
		t.Fatal("dropped while loading")
	}
}

func TestLobbyOutlastsTheGameSilence(t *testing.T) {
	s, url := start(t, func(c *config) { c.silence = 100 * time.Millisecond })
	dial(t, url, "", "s1").expect("room")
	time.Sleep(400 * time.Millisecond)
	if s.hub.count() != 1 {
		t.Fatal("the lobby closed while its host was away sending the code")
	}
}

func TestSilentPlayerIsDroppedAndEmptyRoomCloses(t *testing.T) {
	s, url := start(t, func(c *config) { c.silence, c.loading = 200*time.Millisecond, 0 })
	pair(t, url)
	deadline := time.Now().Add(5 * time.Second)
	for s.hub.count() > 0 {
		if time.Now().After(deadline) {
			t.Fatal("room still open")
		}
		time.Sleep(10 * time.Millisecond)
	}
}

func TestFloodIsCutOff(t *testing.T) {
	_, url := start(t, func(c *config) { c.burst, c.msgsPerSec = 5, 1 })
	a := dial(t, url, "", "s1")
	a.expect("room")
	for i := 0; i < 10; i++ {
		if a.conn.Write(context.Background(), websocket.MessageText, []byte(`{"t":"ping"}`)) != nil {
			break
		}
	}
	a.expectRefused(errBad)
}
