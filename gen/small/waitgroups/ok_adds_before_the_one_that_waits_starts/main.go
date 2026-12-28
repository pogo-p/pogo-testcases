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
	var wg sync.WaitGroup
	b := make(chan int)
	for range 3 {
		wg.Add(1)
		go func() { defer wg.Done(); b <- 1 }()
	}
	go func() { wg.Wait(); close(b) }()
	for range b {
	}
	<-ctx.Done()
}
