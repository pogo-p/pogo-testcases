// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

type stuck struct{}

func (stuck) Read([]byte) (int, error) { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	r, w, _ := os.Pipe()
	w.Write(nil)
	r.Read(nil)
	<-ctx.Done()
}
