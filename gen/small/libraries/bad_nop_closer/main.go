// want: hangs

package main

import (
	"context"
	"io"
	"os/signal"
	"syscall"
)

type slow struct{ c chan int }

func (s slow) Read([]byte) (int, error) { return <-s.c, io.EOF }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	body := io.NopCloser(slow{make(chan int)})
	<-ctx.Done()
	_, _ = body.Read(nil)
}
