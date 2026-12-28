// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type runner interface{ Run() }
type hang struct{ c chan int }

func (h hang) Run() { <-h.c }

type a struct{}

func (a) Run() {}

type svc struct{ r runner }
type opt func(*svc)

func with(r runner) opt { return func(s *svc) { s.r = r } }
func newSvc(os ...opt) *svc {
	s := &svc{r: a{}}
	for _, o := range os {
		o(s)
	}
	return s
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := newSvc(with(hang{make(chan int)}))
	<-ctx.Done()
	s.r.Run()
}
