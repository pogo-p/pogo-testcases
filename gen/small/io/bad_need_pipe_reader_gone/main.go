// want: hangs

package main

import (
	"context"
	"io"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	r, w := io.Pipe()
	go func() { b := make([]byte, 1); r.Read(b) }()
	w.Write([]byte("a"))
	<-ctx.Done()
	w.Write([]byte("b"))
}
