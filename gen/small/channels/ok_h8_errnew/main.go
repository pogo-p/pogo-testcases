// want: exits

package main

import (
	"context"
	"fmt"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	get := func() (chan int, error) {
		if len(os.Args) > 5 {
			return nil, fmt.Errorf("x")
		}
		if err := os.Chdir("."); err != nil {
			return nil, err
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
