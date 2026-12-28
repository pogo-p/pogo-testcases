// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	wg.Add(5)
	<-ctx.Done()
	func() {
		for i := 0; i < len(os.Args)*2; i += 2 {
			for range 2 {
				defer wg.Done()
			}
		}
	}()
	wg.Wait()
}
