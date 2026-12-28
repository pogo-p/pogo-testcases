// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	get := func() (chan int, error) {
		if few {
			return nil, os.ErrNotExist
		}
		c := make(chan int)
		close(c)
		return c, nil
	}
	c, err := get()
	<-ctx.Done()
	if err != nil {
		return
	}
	<-c
}
