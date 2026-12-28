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
	c := make(chan int)
	var once sync.Once
	stop2 := func() { once.Do(func() { close(c) }) }
	go func() { <-ctx.Done(); stop2() }()
	<-ctx.Done()
	stop2()
	<-c
}
