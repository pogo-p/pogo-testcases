// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	d := make(chan int)
	stop2 := context.AfterFunc(ctx, func() { close(d) })
	time.Sleep(1)
	if !stop2() {
		<-d
	}
}
