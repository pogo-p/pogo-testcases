// want: hangs

// tcp-gateway accepts connections until SIGTERM.
//
// Bug: nothing closes the listener, so Accept never returns and main waits for the accept loop.
package main

import (
	"context"
	"log"
	"net"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		log.Fatal(err)
	}
	var wg sync.WaitGroup
	wg.Go(func() {
		for {
			c, err := l.Accept()
			if err != nil {
				return
			}
			_ = c.Close()
		}
	})
	<-ctx.Done()
	wg.Wait()
	log.Print("stopped")
}
