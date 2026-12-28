// want: hangs

package main

import (
	"context"
	"fmt"
	"os/signal"
	"syscall"
)

type shown struct{ f func() }

func (s shown) String() string { s.f(); return "" }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	big := make(chan int)
	_ = fmt.Sprint(shown{func() { <-big }})
	<-ctx.Done()
}
