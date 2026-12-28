// want: exits

package main

import (
	"context"
	"io"
	"os/signal"
	"sync"
	"syscall"
)

type stuck struct{}

func (stuck) Read([]byte) (int, error) { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	r, w := io.Pipe()
	var wg sync.WaitGroup
	wg.Go(func() { io.ReadAll(r) })
	w.Write(nil)
	w.Close()
	wg.Wait()
	<-ctx.Done()
}
