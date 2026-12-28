// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	a, s1 := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer s1()
	b, s2 := signal.NotifyContext(context.Background(), syscall.SIGHUP)
	defer s2()
	<-a.Done()
	<-b.Done()
}
