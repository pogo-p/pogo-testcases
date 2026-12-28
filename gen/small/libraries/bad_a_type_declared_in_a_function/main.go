// want: hangs

package main

import (
	"context"
	"io"
	"os"
	"os/signal"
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

func use(r runner) { r.Run() }
func pick(r runner) runner {
	if len(os.Args) > 5 {
		return easy{}
	}
	return r
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	type local struct{ hang }
	r := pick(local{})
	<-ctx.Done()
	use(r)
}
