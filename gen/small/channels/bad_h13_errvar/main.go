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
	get := func(e error) (chan int, error) {
		if len(os.Args) < 5 {
			return nil, e
		}
		c := make(chan int)
		close(c)
		return c, nil
	}
	c, err := get(os.Chdir("."))
	<-ctx.Done()
	if err != nil {
		return
	}
	<-c
}
