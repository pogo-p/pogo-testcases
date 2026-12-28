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
	println(count(1))
	<-ctx.Done()
}

func count(n int) int {
	xs := []struct{}{{}}
	for i := 0; i < len(xs); i++ {
		xs = append(xs, struct{}{})
	}
	return n + len(xs)
}
