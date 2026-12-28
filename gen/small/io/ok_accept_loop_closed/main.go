// want: exits

package main

import (
	"context"
	"net"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return
	}
	var wg sync.WaitGroup
	wg.Go(func() {
		for {
			if _, err := l.Accept(); err != nil {
				return
			}
		}
	})
	<-ctx.Done()
	l.Close()
	wg.Wait()
}
