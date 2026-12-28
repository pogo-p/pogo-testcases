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
	xs := []string{"a", "b"}
	c := make(chan int)
	<-ctx.Done()
	for _, x := range append(xs, os.Args...) {
		fmt.Println(x)
	}
	<-c
}
