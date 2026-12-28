// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	c2, s2 := signal.NotifyContext(context.Background(), syscall.SIGHUP)
	defer s2()
	<-c2.Done()
	select {}
}
