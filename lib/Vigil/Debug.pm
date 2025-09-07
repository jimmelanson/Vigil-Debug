package Vigil::Debug;

use strict;
use warnings;
use 5.010;
use Fcntl qw(:flock);
use Time::HiRes ();

our $VERSION = '0.01';

sub new {
    my ($class, %opts) = @_;
	$opts{on} //= 0;
	$opts{print} //= 0;
    my $self = {
        _captures     => {},
		_logfile      => '',
		_debug_print  => $opts{print},
		_debug_on     => $opts{on},
		_print_groups => {},
    };
    return bless $self, $class;
}

sub DESTROY {
    my ($self) = @_;
    return unless $self->{_debug_on};
    return unless $self->{_logfile};
    if (open my $fh, '>>', $self->{_logfile}) {
		flock($fh, LOCK_EX) or warn "Could not lock logfile '$self->{_logfile}': $!";
		if($self->{_logfile} =~ /\.json$/i) {
			print $fh $self->get_json, "\n";
		} else {
			foreach my $key (sort keys %{ $self->{_captures} }) {
				foreach my $entry (@{ $self->{_captures}{$key} }) {
					next if %{ $self->{_print_groups} } && !exists $self->{_print_groups}{$entry->{group}};
					my $line = join(' : ',
						$entry->{timestamp},
						$key,
						$entry->{filename},
						$entry->{fileline},
						$entry->{message}
					);
					print $fh "$line\n";
				}
			}
		}
		flock($fh, LOCK_UN);
        close $fh;
    } else {
		warn "Could not open logfile '$self->{_logfile}' for appending: $!";
	}
}

sub debug {
	#$obj->debug('This is where I enter my debug message/values', 'Some Name or Undef', 1, __FILE__, __LINE__);
	#$obj->debug('This is where I enter my degug message/values');
    my ($self, $message, $group, $filename, $fileline) = @_;
	die "SafeDebug object not initialized" unless $self && ref($self) eq __PACKAGE__;
	return unless $self->{_debug_on};
	return unless defined $message;
	my ($package, $subroutine, $line) = (caller(1))[0,3,2];
	$package //= 'main';
	$group ||= 'General';
	$filename ||= 'N/A';
	$fileline ||= 'N/A';
	$subroutine //= 'N/A';
	$line //= 0;
	
	$subroutine =~ s/^[\w:]+::// if defined $subroutine;

	my $key = join(':', $group, $package, $subroutine, $line);
	
	my $micro_timestamp = my $time = Time::HiRes::time();
	my @t_parts = gmtime(int($micro_timestamp));
	my $timestamp = sprintf("%04d-%02d-%02dT%02d:%02d:%02d", $t_parts[5] + 1900, $t_parts[4] + 1, $t_parts[3], $t_parts[2], $t_parts[1], $t_parts[0]);

	# Push a new capture onto the array for this key
	push @{ $self->{_captures}{$key} ||= [] }, {
		message    => $message,
		group      => $group,
		package    => $package,
		subroutine => $subroutine,
		filename   => $filename,
		fileline   => $fileline,
		timestamp  => $timestamp,
		'micro_timestamp' => $micro_timestamp,
	};

	if ( $self->{_debug_print} && ( !%{ $self->{_print_groups} } || exists $self->{_print_groups}{$group} ) ) {
		my $thisfilename = defined $filename && $filename ne 'N/A' ? ($filename =~ s{.*/}{}r) : 'N/A';
		CORE::print ( join(' : ', 'DEBUG', $group, $thisfilename, $fileline, $message) . "\n" );
	}
    return;
}

#Yes, this must appear in this exact spot. DO NOT MOVE IT - THIS MEANS YOU!
use overload
    '&{}' => sub {
        my $self = shift;
        return sub { $self->debug(@_) };
    },
    fallback => 1;
	
sub on { $_[0]->{_debug_on} = $_[1] // 1; }

sub print {
	my ($self, $on_off, @groups) = @_;
	$self->{_debug_print} = $on_off // 1;
	if(@groups) {
		$self->{_print_groups} = { map { $_ => 1 } @groups };
	} else {
		$self->{_print_groups} = {};
	}
}

sub print_all_messages {
    my ($self, $html) = @_;
    return unless $self->{_debug_on};

    my $crlf = $html ? "<br />\n" : "\n";

	CORE::print join($crlf,
		map {
			my $entry = $_;
			my $file = $entry->{filename} eq 'N/A'
				? $entry->{filename}
				: ($entry->{filename} || '') =~ s{.*/}{}r;

			"$entry->{group}:$file:Line $entry->{fileline}: $entry->{message}"
		}
		sort { ($a->{micro_timestamp} // 0) cmp ($b->{micro_timestamp} // 0) }
		grep { 
			# Only include if _print_groups empty or group exists in _print_groups
			!%{ $self->{_print_groups} } || exists $self->{_print_groups}{ $_->{group} }
		}
		map { @{ $self->{_captures}{$_} } }  # flatten captures
		keys %{ $self->{_captures} }
	), $crlf;
}


sub dump {
	my ($self, $html) = @_;
	return unless $self->{_debug_on};
	use Data::Dumper;
	CORE::print Dumper($self->{_captures});
}

sub set_logfile {
    my ($self, $path) = @_;
    die "SafeDebug object not initialized" unless $self && ref($self) eq __PACKAGE__;
    # Extract the directory part
    my ($dir) = $path =~ m{^(.*?)/?[^/]+$};
    $dir =~ s{/$}{};  # remove trailing slash if present
	if(-d $dir) {
        $self->{_logfile} = $path;
	} else {
		warn "Vigil::Debug::set_logfile received a file path that does not have a valid directory path.";
	}
}

sub get_keys { return unless $_[0]->{_debug_on}; return sort keys %{$_[0]->{_captures}}; }

sub get_hash {
    my ($self) = @_;
    return unless $self->{_debug_on};
    my %copy;
    foreach my $key (keys %{ $self->{_captures} }) {
        # shallow copy of array of hashrefs
        $copy{$key} = [ map { { %$_ } } @{ $self->{_captures}{$key} } ];
    }
    return \%copy;
}

sub get_json {
    my ($self) = @_;
	return unless $self->{_debug_on};
    my $hashref = $self->get_hash;
	return {} unless $hashref;
	use JSON::XS;
	my $json = JSON::XS->new->utf8->pretty(1)->canonical(1);  # enable pretty printing
	return $json->encode($hashref);
}

# Enable printing STDERR to browser (and send content-type header if CGI)
sub fatal_to_browser {
	$| = 1;
	# Redirect STDERR to STDOUT
	open(STDERR, ">&STDOUT") or warn "Could not redirect STDERR: $!";
	# If running as CGI, send headers
	if ($ENV{GATEWAY_INTERFACE}) {
		print "Content-type: text/html\n\n<PRE>\n";
	}
}

1;

__END__

=head1 NAME

Vigil::Debug - A utility to help with code and logic debugging, without having to add and remove print statements all the time.

=head1 SYNOPSIS

=over 4

    EXAMPLE 1.
    #!/user/bin/perl
	
    use Vigil::Debug;
    our $debug = Vigil::Debug->new(on => 1, print => 1);
    $debug->set_logfile('/path/to/file.log');
	
    $debug->('I am at the starting point.');
    #Prints to browser: N/A:Line N/A: I am at the starting point.
	
    my $somevar = 100_000;
    my $userentered = 49_999;
    $debug->("Balance of $somevar minus $userentered is: " . ($somevar - $userentered) );
    #Prints to browser: N/A:Line N/A: Balance of 100_000 minus 49_999 is: 50_001

    $debug->('debug entry 1', 'Group 1');
    #Prints to browser: N/A:Line N/A: debug entry 1
	
    $debug->('debug entry 2', 'Group 1');
    #Prints to browser: N/A:Line N/A: debug entry 1
	
    $debug->('debug entry 3', 'Group 1');
    #Prints to browser: N/A:Line N/A: debug entry 1
	
    $debug->('A debug statement with file and line', undef, __FILE__, __LINE__);
    #Prints to browser: yourFileName.pl:123: A debug statement with file and line
	
    my $add_value = 25;
    $debug->("A debug statement with group, file, and line with added value $add_value", 'Group 2', __FILE__, __LINE__);
    #Prints to browser: yourFileName.pl:127: A debug statement with group, file, and line with added value 25
	
    print "Now that the program is exiting, all of the object debug data will be printed to the log file specified.\n";
    exit;
	
=back

This is what would now be printed to the logfile:

    General:N/A:Line N/A: I am at the starting point.
    General:N/A:Line N/A: Balance of 100_000 minus 49_999 is: 50_001
    General:yourFileName.pl:123: A debug statement with file and line
    Group 1:N/A:Line N/A: debug entry 1
    Group 1:N/A:Line N/A: debug entry 1
    Group 1:N/A:Line N/A: debug entry 1
    Group 2:yourFileName.pl:127: A debug statement with group, file, and line with added value 25


=head1 DESCRIPTION

This Perl module was developed to help with debugging during development and beta testing. This
allows you to pepper your script with debugging statements, then turn them on or off in one place.
You don't need to keep adding and removing, or commenting and uncommenting print statements.

This will allow you to immediately print your debug statements to the screen live, or you can save
the print statements to be printed to a log file when the module goes out of scope (program ends).

You also have the option of accessing the debug statements and processing them yourself with the
several object methods.


=head2 CLASS METHODS

=over 4

=item my $obj = Vigil::Debug-E<gt>new(on => 1, print => 1);

Instantiates an instance of the object. The arguments that can be passed are "on" and "print."

If "on" is set to 1, then debugging will occur. Otherwise, the object methods will not do anything.

You can also turn this on and off respectively with the object methods C<$obj-E<gt>on(1);> or C<$obj-E<gt>on(0);>

If "print" is set to 1, then the debugging statements will be printed straight to the browser. You
will need to make sure that proper content-type headers have been set, or that you have called the
class method SafeDebug::fatal_to_browser; first.

You can also turn this on and off respecively with the object methods C<$obj-E<gt>print(1);> or C<$obj-E<gt>print(0);>

=item Vigil::Debug::fatal_to_browser;

This is best used inside a C<BEGIN{}> block at the top of any required file, or in your main file is the
C<BEGIN{}> block is physically after the C<use SafeDebug> statement.

	/main.pl
	#!/usr/bin/perl
	
	use Vigil::Debug;
	
	BEGIN {
		Vigil::Debug::fatal_to_browser;
	}
	
...OR...

	/main.pl
	#!/usr/bin/perl
	
	use Vigil::Debug;
	require 'somefile.lib';
	
	/somefile.lib
	BEGIN {
		Vigil::Debug::fatal_to_browser;
	}

This second option is ideal if you want some code to run BEFORE you get to the code held inside this library.

=back

=head2 OBJECT METHODS

=over 4

=item $obj-E<gt>on( BOOLEAN, LIST_OF_GROUPS )

Turn debugging on: C<$obj-E<gt>on(1);>

Turn debuggin off: C<$obj-E<gt>on(0);>

The default is off (no printing to screen).

=item $obj->print( boolean );

Turning the print on will cause the debug message to be immediately printed to the screen. You will need to make sure headers have already been printed OR that you call the class method Vigil::Debug::fatal_to_browser first.

Turn print to screen on: C<$obj-E<gt>print(1);>

Turn print to screen off: C<$obj-E<gt>print(0);>

Default is off.

This also allows you to specify specific groups that will be printed, rather than printing out every debug statement in your program. You can specify as many group names as you need to.

    $obj->on(1, 'Group A', 'Group B', 'Group Nth' );

To reset the print so that all instances are printed to the screen, simply call the method with no group name arguments.

    $obj->on(1);

I<NOTE: This not only also affects printing to the screen when the debug() method is called, it also affects C<$obj-E<gt>print_all_messages> and logging.>

=item $obj->debug($message, $groupname, __FILE__, __LINE__);

This is the main reporting method of the module. Pepper this wherever you want to and then leave it there. Whenever activated, it will always report the message, name of the file it is physically in, and the line of the file it is physically typed on.

=over 4

=item * $message

The message to log or print.

=item * $groupname

Optional group name for categorizing messages (default: 'General') when reviewing the printed log.

=item * $filename

Optional filename in which the instance of the method is physically located (default: 'N/A').

=item * $line

Optional line number on which the instance of the method is physically located (default: 'N/A').

=back

I strongly urge you to use a group name, and always include __FILE__ and __LINE__. These really do help with debugging. If you don't want to include a group name, you can call the method thus:

    $obj->debug('Your debug message here', undef, __FILE__, __LINE__);
	
...or...

    $obj->('Your debug message here', undef, __FILE__, __LINE__);
	
=item $obj->($message, $groupname, $filename, $line)

This object overloads the C<()> operator, which internally calls the C<debug()> method. 

This allows you to call:

    $obj->('This is a debug message', 'Group name', __FILE__, __LINE__);

as a shorthand for:

    $obj->debug('This is a debug message', 'Group name', __FILE__, __LINE__);


=item $obj->print_all_messages

This will sort the messages in the order they were recorded, then print them to the screen sorted by Group name, file name, then line number.

=item $obj->dump;

    print $obj->dump;
	
This will print the contents of the object to the screen using C<Data::Dumper>.

=item $obj->set_logfile('/path/to/file.log');

If you specify a logfile and the debug is turned on, then when the object goes out of scope (program ends) the contents of the object will be written to the specified file.

If the logfile extension is C<.json>, then the contents will be written in JSON format.

=item my @debug_keys = $obj->get_keys;

This returns all the keys used by the object for storing debug info.

=item my $hash_ref = $obj->get_hash;

Returns a reference to a hash of the contents of the object memory.

This will return a reference to a hash so that you can go through values in the different debug messages.

You can then access the data like this:

	$hashref->{$keyname}{message}         #The user message that was passed to the method.

	$hashref->{$keyname}{package}         #The package executing the code that called this method - it will typically be "main"

	$hashref->{$keyname}{sub}             #The name of the subroutine which called this method.


	$hashref->{$keyname}{filename}        #The physical file name where this method was called.

	$hashref->{$keyname}{fileline}        #The physical line of the file where this method was called.

	$hashref->{$keyname}{micro_timestamp} #The time in microseconds (needed for sorting) when this debug statement was recorded.
	
	$hashref->{$keyname}{timestamp}       #The time in seconds (less precise) when this debug statement was recorded.


=item my $json = $obj->get_json;

This will return a "pretty" version of the contents of the object in JSON format. You can then print it to the screen or to a file to assist with debugging.

    my $json_content = $obj->get_json;
    print $json_content;

...or...

    print $obj->get_json;


=back


=head2 Local Installation

If your host does not allow you to install from CPAN, then you can install this module locally two ways:

=over 4

=item * Same Directory

In the same directory as your script, create a subdirectory called "Vigil". Then add these two lines, in this order, to your script:

	use lib '.';           # Add current directory to @INC
	use Vigil::Debug;      # Now Perl can find the module in the same dir
	
	#Then call it as normal:
	my $debug = Vigil::Debug->new;

=item * In a different directory

First, create a subdirectory called "Vigil" then add it to C<@INC> array through a C<BEGIN{}> block in your script:

	#!/usr/bin/perl
	BEGIN {
		push(@INC, '/path/on/server/to/Vigil');
	}
	
	use Vigil::Debug;
	
	#Then call it as normal:
	my $debug = Vigil::Debug->new;

=back

=head1 AUTHOR

Jim Melanson (jmelanson1965@gmail.com).

License: Use it as you will, and don't pretend you wrote it - be a mensch.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING
BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

=cut
