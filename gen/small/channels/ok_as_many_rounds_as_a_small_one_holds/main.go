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
	_ = &wg
	c := make(chan int, 10)
	for range 10 {
		c <- 1
	}
	<-ctx.Done()
}
