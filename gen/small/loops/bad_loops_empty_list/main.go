// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

var on bool

type T struct{ n []int }

func (t *T) add(x int) { t.n = append(t.n, x) }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	done := make(chan int)
	t := &T{}
	if len(os.Args) > 1 {
		t.add(1)
	}
	go func() {
		for {
			for range t.n {
				done <- 1
			}
			t.n = append([]int{}, t.n...)
			time.Sleep(time.Millisecond)
		}
	}()
	<-sig
	<-done // never comes
}
