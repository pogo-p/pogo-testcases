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
	type cfg struct {
		A int
		F func() `json:"-"`
	}
	<-ctx.Done()
	fmt.Println(cfg{F: func() { select {} }})
}
