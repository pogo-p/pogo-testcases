// want: exits

package main

import (
	"context"
	"fmt"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	done = true
	<-ctx.Done()
	fmt.Print(spin())
}

var done bool

func spin() int {
	n := 0
	for !done {
		n++
	}
	return n
}
func init() {
}
