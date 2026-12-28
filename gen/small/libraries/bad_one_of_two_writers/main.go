// want: hangs

package main

import (
	"context"
	"io"
	"os"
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

type ends struct{}

func (ends) Write(p []byte) (int, error) { <-ch; return len(p), nil }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var w io.Writer = ends{}
	if len(os.Args) > 1 {
		w = stuck{}
	}
	<-ctx.Done()
	_, _ = strings.NewReader("a").WriteTo(w)
}
