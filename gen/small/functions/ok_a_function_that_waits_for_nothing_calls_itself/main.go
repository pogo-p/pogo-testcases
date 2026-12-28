// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func fact(n int) int {
	if n < 2 {
		return 1
	}
	return n * fact(n-1)
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	println(fact(len(os.Args)))
	<-ctx.Done()
}
