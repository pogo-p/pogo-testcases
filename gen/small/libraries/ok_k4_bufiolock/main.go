// want: exits

package main

import (
	"bufio"
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	h := &hw{}
	l := bufio.NewWriter(h)
	<-ctx.Done()
	l.WriteString("bye")
	l.Flush()
}

type hw struct{ mu sync.Mutex }

func (w *hw) Write(p []byte) (int, error) { w.mu.Lock(); defer w.mu.Unlock(); return len(p), nil }
