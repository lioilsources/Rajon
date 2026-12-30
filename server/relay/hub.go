package main

import (
	"crypto/rand"
	"encoding/binary"
	"encoding/json"
	"errors"
	"math/big"
	"strings"
	"sync"
	"time"
	"unicode/utf8"
)

// The relay never runs the game. Every device simulates the same world and sends
// only what its player pressed; the relay passes that on in order.
//
// What it does own is the tick count per player. When somebody drops, the others
// must all stop using that player's input from the same tick on, or their worlds
// drift apart. The relay is the one place that knows which ticks it passed on.

const (
	protocolVersion = 1
	maxPlayers      = 8
	minPlayers      = 2
	maxMessage      = 8 << 10
	maxName         = 24
	inputHeader     = 5                                 // u32 first tick, u8 tick count
	codeAlphabet    = "ABCDEFGHJKMNPQRSTUVWXYZ23456789" // no 0/O, 1/I/L
	codeLength      = 5
)

// Error codes sent to the app, which has the texts for them.
var (
	errVersion  = errors.New("version")
	errNotFound = errors.New("notFound")
	errFull     = errors.New("full")
	errRunning  = errors.New("running")
	errBusy     = errors.New("busy")
	errBad      = errors.New("bad")
)

type message struct {
	binary bool
	data   []byte
}

// client is one connection. The connection's writer drains out.
type client struct {
	out  chan message
	stop func() // ends the connection; safe to call more than once

	room *room
	slot int
	name string
	info json.RawMessage
	next uint32 // the next tick expected from this player
	rtt  int    // ms there and back, as the player measured it
	gone bool
}

type room struct {
	mu      sync.Mutex
	code    string
	sim     string // build of the game rules: all players need the same one
	players [maxPlayers]*client
	host    int
	running bool
	started time.Time
	closed  bool
}

type hub struct {
	mu       sync.Mutex
	rooms    map[string]*room
	maxRooms int
}

func newHub(maxRooms int) *hub {
	return &hub{rooms: map[string]*room{}, maxRooms: maxRooms}
}

// hello is the first message on a connection. An empty room opens a new one.
type hello struct {
	T    string          `json:"t"`
	V    int             `json:"v"`
	Sim  string          `json:"sim"`
	Room string          `json:"room"`
	Name string          `json:"name"`
	Info json.RawMessage `json:"info"`
}

type playerView struct {
	Slot int             `json:"slot"`
	Name string          `json:"name"`
	RTT  int             `json:"rtt"`
	Info json.RawMessage `json:"info,omitempty"`
}

func (h *hub) join(c *client, msg hello) error {
	name := strings.TrimSpace(msg.Name)
	if msg.T != "hello" || name == "" || utf8.RuneCountInString(name) > maxName || msg.Sim == "" || len(msg.Sim) > 64 {
		return errBad
	}
	if msg.V != protocolVersion {
		return errVersion
	}
	c.name, c.info = name, msg.Info

	if msg.Room == "" {
		r, err := h.open(msg.Sim)
		if err != nil {
			return err
		}
		return r.add(c, msg.Sim)
	}
	h.mu.Lock()
	r := h.rooms[strings.ToUpper(msg.Room)]
	h.mu.Unlock()
	if r == nil {
		return errNotFound
	}
	return r.add(c, msg.Sim)
}

func (h *hub) open(sim string) (*room, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if len(h.rooms) >= h.maxRooms {
		return nil, errBusy
	}
	code := randomCode()
	for h.rooms[code] != nil {
		code = randomCode()
	}
	r := &room{code: code, sim: sim}
	h.rooms[code] = r
	return r, nil
}

func (h *hub) count() int {
	h.mu.Lock()
	defer h.mu.Unlock()
	return len(h.rooms)
}

func randomCode() string {
	b := make([]byte, codeLength)
	for i := range b {
		n, err := rand.Int(rand.Reader, big.NewInt(int64(len(codeAlphabet))))
		if err != nil {
			panic(err)
		}
		b[i] = codeAlphabet[n.Int64()]
	}
	return string(b)
}

func (r *room) add(c *client, sim string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	switch {
	case r.closed:
		return errNotFound
	case r.sim != sim:
		return errVersion
	case r.running:
		return errRunning
	}
	for i, p := range r.players {
		if p == nil {
			r.players[i] = c
			c.room, c.slot = r, i
			r.announce()
			return nil
		}
	}
	return errFull
}

// leave takes c out of its room; the last one out closes it.
func (h *hub) leave(c *client) {
	r := c.room
	if r == nil {
		return
	}
	r.mu.Lock()
	empty := r.drop(c)
	r.mu.Unlock()
	if empty {
		h.mu.Lock()
		delete(h.rooms, r.code)
		h.mu.Unlock()
	}
}

func (r *room) drop(c *client) (empty bool) {
	if c.gone {
		return false
	}
	c.gone = true
	r.players[c.slot] = nil
	first := -1
	for i, p := range r.players {
		if p != nil {
			first = i
			break
		}
	}
	if first < 0 {
		r.closed = true
		return true
	}
	if r.host == c.slot {
		r.host = first
	}
	if r.running {
		// Queued behind all of c's input, so everyone has every tick below this one.
		r.sendJSON(nil, map[string]any{"t": "left", "slot": c.slot, "tick": c.next, "host": r.host})
	} else {
		r.announce()
	}
	return false
}

func (r *room) views() []playerView {
	out := []playerView{}
	for i, p := range r.players {
		if p != nil {
			out = append(out, playerView{i, p.name, p.rtt, p.info})
		}
	}
	return out
}

// announce tells everyone in the lobby who is there and which slot is theirs.
func (r *room) announce() {
	views := r.views()
	for _, p := range r.players {
		if p != nil {
			p.sendJSON(map[string]any{"t": "room", "code": r.code, "you": p.slot, "host": r.host, "players": views})
		}
	}
}

// text handles a control message from c.
func (r *room) text(c *client, data []byte) error {
	var msg struct {
		T    string          `json:"t"`
		Data json.RawMessage `json:"data"`
		Tick uint32          `json:"tick"`
		FP   uint32          `json:"fp"`
		TS   int64           `json:"ts"`
		RTT  int             `json:"rtt"`
	}
	if err := json.Unmarshal(data, &msg); err != nil {
		return errBad
	}
	r.mu.Lock()
	defer r.mu.Unlock()
	if c.gone {
		return nil
	}
	switch msg.T {
	case "ping":
		// Everyone gets these with the start and works out the same input delay.
		c.rtt = min(max(msg.RTT, 0), 2000)
		c.sendJSON(map[string]any{"t": "pong", "ts": msg.TS})
	case "start":
		// A start from somebody who just lost the host seat, or twice, is no offence.
		views := r.views()
		if c.slot != r.host || r.running || len(views) < minPlayers {
			return nil
		}
		r.running, r.started = true, time.Now()
		r.sendJSON(nil, map[string]any{"t": "start", "data": msg.Data, "players": views})
	case "hash":
		if r.running {
			r.sendJSON(c, map[string]any{"t": "hash", "slot": c.slot, "tick": msg.Tick, "fp": msg.FP})
		}
	default:
		return errBad
	}
	return nil
}

// playing tells whether the game runs and everybody has had time to load it.
func (r *room) playing(loading time.Duration) (running, loaded bool) {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.running, r.running && time.Since(r.started) > loading
}

// input passes a run of ticks on: u32 first tick, u8 count, then bytes only the
// game understands. The others get it with the sender's slot in front.
func (r *room) input(c *client, data []byte) error {
	if len(data) < inputHeader || data[4] == 0 {
		return errBad
	}
	r.mu.Lock()
	defer r.mu.Unlock()
	if c.gone {
		return nil
	}
	if !r.running || binary.BigEndian.Uint32(data) != c.next {
		return errBad
	}
	c.next += uint32(data[4])
	out := make([]byte, 0, len(data)+1)
	out = append(append(out, byte(c.slot)), data...)
	r.send(c, message{binary: true, data: out})
	return nil
}

func (r *room) sendJSON(except *client, v any) {
	data, err := json.Marshal(v)
	if err != nil {
		return
	}
	r.send(except, message{data: data})
}

func (r *room) send(except *client, m message) {
	for _, p := range r.players {
		if p != nil && p != except {
			p.send(m)
		}
	}
}

func (c *client) sendJSON(v any) {
	if data, err := json.Marshal(v); err == nil {
		c.send(message{data: data})
	}
}

// send never blocks the room: a client that cannot keep up is disconnected.
func (c *client) send(m message) {
	select {
	case c.out <- m:
	default:
		c.stop()
	}
}
