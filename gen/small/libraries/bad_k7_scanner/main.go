// want: hangs

package main

import (
	"bufio"
	"context"
	"io"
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
	l := bufio.NewScanner(chw{c})
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
	l.Scan()
}

type chw struct{ c chan int }

func (w chw) Read(p []byte) (int, error) { w.c <- 1; return 0, io.EOF }
