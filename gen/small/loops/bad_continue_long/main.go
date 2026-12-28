// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 1)
	<-ctx.Done()
	i := 0
	for {
		if i < 3 {
			i++
			if len(os.Args) > 5 {
				continue
			}
			c <- 1
			continue
		}
		break
	}
}
