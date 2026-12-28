// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var mu sync.Mutex
	var l sync.Locker = &mu
	l.Lock()
	l.Unlock()
	mu.Lock()
	<-ctx.Done()
}
