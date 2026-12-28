// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	m := map[int]bool{1: true}
	<-ctx.Done()
	for len(m) > 0 {
		for k := range m {
			delete(m, k)
		}
		time.Sleep(time.Second)
	}
}
