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
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	wg.Add(3)
	<-ctx.Done()
	func() {
		for range 3 {
			defer func() {
				if len(os.Args) < 5 {
					_ = recover()
				}
				wg.Done()
			}()
		}
		panic("x")
	}()
	wg.Wait()
}
