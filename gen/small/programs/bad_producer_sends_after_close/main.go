// want: crashes

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	jobs := make(chan int, 4)
	go func() {
		for {
			select {
			case jobs <- 1:
			default:
			}
			time.Sleep(5 * time.Millisecond)
		}
	}()
	go func() {
		for range jobs {
		}
	}()
	<-ctx.Done()
	close(jobs)
	time.Sleep(200 * time.Millisecond)
}
