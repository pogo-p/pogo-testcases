// want: hangs

package main

import (
	"context"
	"io"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int)
	go func() {
		for {
			select {
			case <-c:
			case <-ctx.Done():
				return
			}
		}
	}()
	w := io.MultiWriter(os.Stderr, chw{c})
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
	io.WriteString(w, "x")
}

type chw struct{ c chan int }

func (w chw) Write(p []byte) (int, error) { w.c <- 1; return len(p), nil }
