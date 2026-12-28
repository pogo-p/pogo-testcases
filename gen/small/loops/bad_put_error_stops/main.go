// want: hangs

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	ch := make(chan int)
	put := func(n int) error {
		if n == 5 {
			return errors.New("x")
		}
		ch <- n
		return nil
	}
	go func() {
		for _, n := range []int{4, 5} {
			if err := put(n); err != nil {
				return
			}
		}
	}()
	<-ch
	<-ctx.Done()
	<-ch
}
