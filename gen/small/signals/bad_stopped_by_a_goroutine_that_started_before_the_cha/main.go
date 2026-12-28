// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	var c chan os.Signal
	begin, end := make(chan int), make(chan int)
	go func() { <-begin; signal.Stop(c); close(end) }()
	c = make(chan os.Signal, 1)
	signal.Notify(c, os.Interrupt, syscall.SIGTERM)
	close(begin)
	o := make(chan os.Signal, 1)
	signal.Notify(o, os.Interrupt, syscall.SIGTERM)
	<-end
	<-c
}
