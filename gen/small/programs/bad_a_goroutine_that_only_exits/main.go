// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"runtime"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	_ = ctx
	d := make(chan int)
	go func() { defer close(d); go runtime.Goexit(); select {} }()
	<-d
}
