// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &sv{}
	if len(os.Args) > 5 {
		s.srv = make(chan int)
		go func() { <-s.srv }()
	}
	<-ctx.Done()
	if s.srv != nil {
		s.srv <- 1
	}
}

type sv struct{ srv chan int }

func init() {
}
