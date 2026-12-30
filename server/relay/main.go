// Command relay passes player input between devices playing one game of Rajón
// (docs/sit.md). No accounts, nothing on disk, no player names in the log.
package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"sync"
	"sync/atomic"
	"syscall"
	"time"

	"github.com/coder/websocket"
)

type config struct {
	trustProxy bool // behind cloudflared: take the address from CF-Connecting-IP
	maxRooms   int
	maxPerIP   int
	helloWait  time.Duration
	silence    time.Duration // nothing from a player for this long in a game: they are gone
	loading    time.Duration // the same right after the start, while slow phones build the world
	lobbyWait  time.Duration // the same in the lobby, where people leave the app to send the code
	outBuffer  int
	msgsPerSec float64
	burst      float64
	writeWait  time.Duration
}

var defaults = config{
	maxRooms:   200,
	maxPerIP:   16,
	helloWait:  5 * time.Second,
	silence:    10 * time.Second,
	loading:    30 * time.Second,
	lobbyWait:  2 * time.Minute,
	outBuffer:  1024,
	msgsPerSec: 90,
	burst:      300,
	writeWait:  5 * time.Second,
}

type server struct {
	cfg   config
	hub   *hub
	mu    sync.Mutex
	perIP map[string]int
}

func newServer(cfg config) *server {
	return &server{cfg: cfg, hub: newHub(cfg.maxRooms), perIP: map[string]int{}}
}

func (s *server) handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, _ *http.Request) {
		fmt.Fprintf(w, "ok rooms=%d\n", s.hub.count())
	})
	mux.HandleFunc("GET /ws", s.ws)
	return mux
}

func (s *server) ip(r *http.Request) string {
	if s.cfg.trustProxy {
		if ip := r.Header.Get("CF-Connecting-IP"); ip != "" {
			return ip
		}
	}
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		return r.RemoteAddr
	}
	return host
}

func (s *server) enter(ip string) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.perIP[ip] >= s.cfg.maxPerIP {
		return false
	}
	s.perIP[ip]++
	return true
}

func (s *server) exit(ip string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.perIP[ip]--; s.perIP[ip] <= 0 {
		delete(s.perIP, ip)
	}
}

func (s *server) ws(w http.ResponseWriter, r *http.Request) {
	ip := s.ip(r)
	if !s.enter(ip) {
		http.Error(w, "too many connections", http.StatusTooManyRequests)
		return
	}
	defer s.exit(ip)

	conn, err := websocket.Accept(w, r, nil)
	if err != nil {
		return
	}
	defer conn.CloseNow()
	conn.SetReadLimit(maxMessage)

	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	c := &client{out: make(chan message, s.cfg.outBuffer), stop: cancel}

	if err := s.greet(ctx, conn, c); err != nil {
		refuse(conn, err)
		return
	}
	defer s.hub.leave(c)
	go s.write(ctx, conn, c)

	if err := s.read(ctx, conn, c); errors.Is(err, errBad) {
		refuse(conn, err)
	}
}

func refuse(conn *websocket.Conn, err error) {
	reason := "bad"
	for _, known := range []error{errVersion, errNotFound, errFull, errRunning, errBusy} {
		if errors.Is(err, known) {
			reason = known.Error()
		}
	}
	// The app reads the reason of the close frame.
	conn.Close(websocket.StatusPolicyViolation, reason)
}

func (s *server) greet(ctx context.Context, conn *websocket.Conn, c *client) error {
	ctx, cancel := context.WithTimeout(ctx, s.cfg.helloWait)
	defer cancel()
	kind, data, err := conn.Read(ctx)
	if err != nil {
		return err
	}
	var msg hello
	if kind != websocket.MessageText || json.Unmarshal(data, &msg) != nil {
		return errBad
	}
	return s.hub.join(c, msg)
}

func (s *server) read(ctx context.Context, conn *websocket.Conn, c *client) error {
	tokens, last := s.cfg.burst, time.Now()
	var seen atomic.Int64
	seen.Store(last.UnixMilli())
	go s.watch(ctx, c, &seen)
	for {
		kind, data, err := conn.Read(ctx)
		if err != nil {
			return err
		}
		now := time.Now()
		seen.Store(now.UnixMilli())
		tokens = min(s.cfg.burst, tokens+now.Sub(last).Seconds()*s.cfg.msgsPerSec) - 1
		last = now
		if tokens < 0 {
			return errBad
		}
		if kind == websocket.MessageBinary {
			err = c.room.input(c, data)
		} else {
			err = c.room.text(c, data)
		}
		if err != nil {
			return err
		}
	}
}

// watch disconnects a player who went silent: the others wait for their input.
func (s *server) watch(ctx context.Context, c *client, seen *atomic.Int64) {
	tick := time.NewTicker(min(time.Second, s.cfg.silence/2))
	defer tick.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case now := <-tick.C:
			limit := s.cfg.lobbyWait
			switch running, loaded := c.room.playing(s.cfg.loading); {
			case loaded:
				limit = s.cfg.silence
			case running:
				limit = s.cfg.loading
			}
			if now.Sub(time.UnixMilli(seen.Load())) > limit {
				c.stop()
				return
			}
		}
	}
}

func (s *server) write(ctx context.Context, conn *websocket.Conn, c *client) {
	defer c.stop()
	for {
		select {
		case <-ctx.Done():
			return
		case m := <-c.out:
			kind := websocket.MessageText
			if m.binary {
				kind = websocket.MessageBinary
			}
			wctx, cancel := context.WithTimeout(ctx, s.cfg.writeWait)
			err := conn.Write(wctx, kind, m.data)
			cancel()
			if err != nil {
				return
			}
		}
	}
}

func main() {
	if len(os.Args) > 1 && os.Args[1] == "check" {
		check()
		return
	}
	cfg := defaults
	cfg.trustProxy = os.Getenv("RELAY_TRUST_PROXY") == "1"
	addr := os.Getenv("RELAY_ADDR")
	if addr == "" {
		addr = ":8098"
	}
	srv := &http.Server{Addr: addr, Handler: newServer(cfg).handler(), ReadHeaderTimeout: 5 * time.Second}
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	go func() {
		<-ctx.Done()
		sctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		defer cancel()
		_ = srv.Shutdown(sctx)
	}()
	slog.Info("relay listening", "addr", addr)
	if err := srv.ListenAndServe(); !errors.Is(err, http.ErrServerClosed) {
		slog.Error("relay stopped", "err", err)
		os.Exit(1)
	}
}

// check is the container's health check: the image has no shell and no curl.
func check() {
	addr := os.Getenv("RELAY_ADDR")
	if addr == "" {
		addr = ":8098"
	}
	client := http.Client{Timeout: 3 * time.Second}
	resp, err := client.Get("http://127.0.0.1" + addr + "/healthz")
	if err != nil || resp.StatusCode != http.StatusOK {
		os.Exit(1)
	}
}
