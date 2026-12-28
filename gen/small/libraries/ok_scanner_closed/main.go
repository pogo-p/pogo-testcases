// want: exits

package main

import (
	"bufio"
	"context"
	"io"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()

	r, w := io.Pipe()
	done := make(chan struct{})
	go func() {
		defer close(done)
		s := bufio.NewScanner(r)
		for s.Scan() {
			_ = s.Text()
		}
	}()
	<-ctx.Done()
	_ = w.Close()
	<-done
}
