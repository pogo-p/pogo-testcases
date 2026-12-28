// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

var few = len(os.Args) < 5

type svc struct {
	mu         sync.Mutex
	stop, done chan int
	n          int
}

func (s *svc) start() { s.stop, s.done = make(chan int), make(chan int); go serve(s.stop, s.done) }
func (s *svc) halt() {
	if s.stop != nil {
		close(s.stop)
		<-s.done
		s.stop = nil
	}
}
func (s *svc) lockedStart()     { s.mu.Lock(); defer s.mu.Unlock(); s.start() }
func (s *svc) restart()         { s.mu.Lock(); defer s.mu.Unlock(); s.halt(); s.start() }
func (s *svc) end()             { s.mu.Lock(); defer s.mu.Unlock(); s.halt() }
func serve(stop, done chan int) { <-stop; close(done) }

var shared svc

func wipe(c *chan int) { *c = nil }

type req struct {
	n     int
	reply chan int
}
type wrap struct {
	req
	m int
}

func answer(in chan req) {
	for r := range in {
		r.reply <- 1
	}
}
func answers(in chan *req) {
	for r := range in {
		r.reply <- 1
	}
}
func call(in chan req) { r := req{reply: make(chan int)}; in <- r; <-r.reply }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	s := &svc{}
	in, refs, two := make(chan req), make(chan *req), make(chan req, 2)
	_, _, _, _ = s, in, refs, two
	for range 2 {
		a, b := req{reply: make(chan int, 1)}, req{reply: make(chan int, 1)}
		two <- a
		two <- b
		(<-two).reply <- 1
		<-b.reply
		(<-two).reply <- 1
		<-a.reply
	}
	<-ctx.Done()
}
