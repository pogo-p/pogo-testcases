// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

var done bool

func spin() int {
	n := 0
	for !done {
		n++
	}
	return n
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	spin()
}
