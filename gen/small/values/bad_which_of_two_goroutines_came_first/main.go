// want: hangs, rarely

package main

import (
	"context"
	"encoding/json"
	"errors"
	"iter"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"
)

var _, _, _, _, _, _ = json.Marshal, errors.New, os.Args, strings.Split, time.Now, iter.Pull[int]

type conf struct {
	Host string
	n    int
}

type link struct{ next *link }

var errDone, errLast = errors.New("done"), errors.New("last")

func odd() bool { return sum(9) == 5 }

func sum(n int) int {
	s := 0
	for i := range n {
		s += i * i
	}
	return s
}

func pick(n int) int {
	if len(os.Args) > n {
		return 1
	}
	return 2
}

func two(yield func(int) bool) { _ = yield(1) && yield(2) }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 2)
	for i := range 2 {
		go func() { time.Sleep(time.Second); c <- i + 1 }()
	}
	if a := <-c; a*a == 4 {
		select {}
	}
	<-ctx.Done()
}
