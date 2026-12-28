// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func grow(n int) int {
	xs := []int{1}
	for i := 0; i < len(xs); i++ {
		xs = append(xs, i)
	}
	return len(xs) + n
}

func skip() int {
	n := 0
	for i := 0; i != 3; i += 2 {
		n++
	}
	return n
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	n := 0
	for range make([]int, 100) {
		n++
	}
	println(n)
	<-ctx.Done()
}
