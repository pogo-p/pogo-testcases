// want: crashes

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
	c, d := make(chan int, 100), make(chan int)
	go func() { c <- 1; c <- 1; close(d); close(d) }()
	<-ctx.Done()
}
