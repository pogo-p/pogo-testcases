// want: exits

package main

import (
	"context"
	"io"
	"os/signal"
	"strings"
	"syscall"
)

var _ io.Reader = zero{}
var ch = make(chan int)

type zero struct{}

func (zero) Read([]byte) (int, error) { return 0, nil }

type stuck struct{}

func (stuck) Write(p []byte) (int, error) { ch <- 1; return len(p), nil }

type runner interface{ Run() }
type easy struct{}
type hang struct{}

func (easy) Run() {}
func (hang) Run() { <-ch }

type svc struct{ r runner }

type fine struct{}

func (fine) Write(p []byte) (int, error) { return len(p), nil }
func dump(w io.Writer)                   { _, _ = strings.NewReader("a").WriteTo(w) }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	go dump(stuck{})
	<-ctx.Done()
	dump(fine{})
}
