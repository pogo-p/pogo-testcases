// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	c := make(chan os.Signal, 1)
	signal.Notify(c, syscall.SIGTERM)
	_ = syscall.Kill(syscall.Getpid(), syscall.SIGTERM)
	<-c
}
