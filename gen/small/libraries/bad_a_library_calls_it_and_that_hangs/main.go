// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sort"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int)
	sort.Slice([]int{2, 1}, func(i, j int) bool { c <- 1; return i < j })
}
