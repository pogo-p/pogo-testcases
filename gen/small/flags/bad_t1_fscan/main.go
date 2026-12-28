// want: hangs

package main

import (
	"context"
	"fmt"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	r, _, _ := os.Pipe()
	os.Stdin = r
	<-ctx.Done()
	var s string
	fmt.Fscanln(os.Stdin, &s)
}
