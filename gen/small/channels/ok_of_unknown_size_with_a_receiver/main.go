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
	go func() { <-c }()
	<-ctx.Done()
	c <- 1
}
