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
	hup := make(chan os.Signal, 1)
	signal.Notify(hup, syscall.SIGHUP)
	defer signal.Stop(hup)
	var mu sync.Mutex
	n := 0
	for {
		select {
		case <-hup:
			mu.Lock()
			n++
			mu.Unlock()
		case <-ctx.Done():
			return
		}
	}
}
