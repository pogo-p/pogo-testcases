// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	var mu sync.Mutex
	f := func(n int) {
		if n > 1 {
			return
		}
		mu.Lock()
		defer mu.Unlock()
	}
	for ctx.Err() == nil {
		f(len(os.Args))
		time.Sleep(1)
	}
}
