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
	c := make(chan int, len(os.Args)-1)
	<-ctx.Done()
	select {
	case c <- 1:
	default:
	}
}
