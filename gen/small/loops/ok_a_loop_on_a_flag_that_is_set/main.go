// want: exits

package main

import (
	"context"
	"fmt"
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
	done = true
	<-ctx.Done()
	fmt.Print(spin())
}
