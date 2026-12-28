// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	done := make(chan int)
	undo := context.AfterFunc(ctx, func() { close(done) })
	undo()
	<-done
}
