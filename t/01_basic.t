#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
#use FindBin;
#use lib "$FindBin::Bin/../lib";
use Vigil::Debug;

our $obj = Vigil::Debug->new;
$obj->on(1);
ok($obj->{_debug_on} == 1, 'on() is working');

$obj->('Add first main package statement.', 'NoSub', __FILE__, __LINE__);

$obj->print(1, 'NoSub');
ok($obj->{_debug_print} == 1, 'print() semaphore is working');
ok($obj->{_print_groups}{'NoSub'} == 1, 'print() group name is working');

$obj->print(0, '');

&test1;
&test2;

my $hash_ref = $obj->get_hash;
my @obj_keys = $obj->get_keys;
my $iterator = 0;
foreach my $key (@obj_keys) {
	$iterator++;
	ok($hash_ref->{$key}[0]{message} eq $obj->{_captures}{$key}[0]{message}, "Key test $iterator is valid.");
}

done_testing();

sub test1 {
	$obj->('This first test is valid', 'InSubs', __FILE__, __LINE__);
}

sub test2 {
	$obj->('This second test is valid', 'InSubs', __FILE__, __LINE__);
}

1;	
