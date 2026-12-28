// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 1)
	n := 0
	xs := []int{1}
	for i := 0; i < len(xs); i++ {
		xs = append(xs, i)
		n++
		time.Sleep(time.Millisecond) // or it takes all the memory
	}
	println(n, cap(c))
	<-ctx.Done()
}
