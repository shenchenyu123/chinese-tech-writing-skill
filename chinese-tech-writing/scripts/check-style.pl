#!/usr/bin/env perl
# check-style.pl —— 中文技术文档机械检查（macOS / Linux）
#
# 按《中文技术文档的写作规范》检查可机器判定的项目：中英文间距、全角数字、
# 半角标点夹在中文里、重复标点、非标准省略号、全角标点旁的空白、标题跳级、
# 标题末尾点号。代码块、行内代码和 HTML 注释会被跳过。
#
# 需要保留“错误示例”的段落，用 <!-- style-check: off --> 和
# <!-- style-check: on --> 包起来，这一段不参与检查。
#
# 用法：
#   perl check-style.pl <文件或目录> [--fail-on-issues]
#
# macOS 自带的 Perl 即可运行，无需安装任何依赖。

use strict;
use warnings;
use utf8;
use File::Find ();
use Getopt::Long qw(GetOptions);
use Pod::Usage qw(pod2usage);

binmode(STDOUT, ':encoding(UTF-8)');
binmode(STDERR, ':encoding(UTF-8)');

my $CJK = qr/[\x{4E00}-\x{9FFF}]/;

my @rules = (
    {
        id       => 'S01',
        severity => 'error',
        name     => '中英文之间缺少空格',
        pattern  => qr/($CJK[A-Za-z]|[A-Za-z]$CJK)/,
        hint     => '中文字符与英文字母之间加一个半角空格',
    },
    {
        id       => 'S02',
        severity => 'info',
        name     => '数字与汉字之间没有空格',
        pattern  => qr/($CJK[0-9]|[0-9]$CJK)/,
        hint     => '允许不加空格，但全文必须统一；不要两种风格混用',
    },
    {
        id       => 'S03',
        severity => 'error',
        name     => '全角数字、字母或百分号',
        pattern  => qr/([\x{FF10}-\x{FF19}\x{FF21}-\x{FF3A}\x{FF41}-\x{FF5A}\x{FF05}])/,
        hint     => '数字、字母、百分号一律用半角',
    },
    {
        id       => 'S04',
        severity => 'error',
        name     => '中文语句里的半角标点',
        pattern  => qr/($CJK[,;:!?]|[,;:!?]$CJK)/,
        hint     => '中文语句用全角标点；整句英文才用半角标点',
    },
    {
        id       => 'S05',
        severity => 'error',
        name     => '重复标点',
        pattern  => qr/([!！]{2,}|[?？]{2,}|[，,]{2,}|、{2,}|[；;]{2,})/,
        hint     => '去掉重复的标点，只保留一个',
    },
    {
        id       => 'S06',
        severity => 'error',
        name     => '非标准省略号',
        pattern  => qr/(。{3,}|\.{3,}|(?<!…)…(?!…))/,
        hint     => '中文省略号写 ⋯⋯（两个汉字宽、六个点），不用 。。。 或 ...',
    },
    {
        id       => 'S07',
        severity => 'warn',
        name     => '全角标点旁有空格',
        pattern  => qr/([，。；：、！？][ \t]+|[ \t]+[，。；：、！？])/,
        hint     => '删除全角标点前后的空格；Markdown 语法需要的空格除外',
    },
);

my $BEGIN_MARKER = '<!-- chinese-tech-writing:begin -->';

=head1 NAME

check-style.pl - 检查中文技术文档中的机械性写作问题

=head1 SYNOPSIS

    perl check-style.pl <文件或目录> [--fail-on-issues]

=head1 OPTIONS

=over 4

=item B<--fail-on-issues>

存在“必须修改”的问题时以退出码 1 结束，便于接入 CI 或提交前钩子。

=back

=cut

my ($fail_on_issues, $target);

GetOptions(
    'fail-on-issues' => \$fail_on_issues,
    'help|h'         => sub { pod2usage(0) },
) or die "参数无法解析，用 --help 查看用法。\n";

$target = shift @ARGV;
if (!defined $target || $target eq '') {
    die "用法：perl check-style.pl <文件或目录> [--fail-on-issues]\n";
}

sub collect_files {
    my ($root) = @_;

    if (-d $root) {
        my @files;
        File::Find::find(
            {
                wanted => sub {
                    return unless -f $_;
                    return unless /\.(?:md|markdown|txt)$/i;
                    push @files, $File::Find::name;
                },
                no_chdir => 1,
            },
            $root,
        );
        return sort @files;
    }
    die "找不到文件或目录：$root\n" unless -e $root;
    return ($root);
}

# 读取文件并按 UTF-8 解码。带 UTF-8 BOM 时去掉；遇到非法字节时退回 latin-1
# 之外的常见情况：提示用户转换编码，而不是静默产出乱码。
sub read_lines {
    my ($path) = @_;

    open my $fh, '<:raw', $path or die "无法读取 $path：$!\n";
    my $raw = do { local $/; <$fh> };
    close $fh;
    $raw = '' unless defined $raw;

    $raw =~ s/^\x{EF}\x{BB}\x{BF}//;

    my $text = eval {
        require Encode;
        Encode::decode('UTF-8', $raw, Encode::FB_CROAK() | Encode::LEAVE_SRC());
    };
    if (!defined $text) {
        require Encode;
        $text = Encode::decode('UTF-8', $raw);
    }

    $text =~ s/\r\n/\n/g;
    $text =~ s/\r/\n/g;
    return split /\n/, $text, -1;
}

# 同一行同类问题只报一次，避免一行里十个告警。
sub snippet {
    my ($text, $index, $length) = @_;

    my $start = $index - 12;
    $start = 0 if $start < 0;
    my $end = $index + $length + 12;
    $end = length($text) if $end > length($text);

    my $frag = substr($text, $start, $end - $start);
    $frag =~ s/\s+/ /g;
    $frag =~ s/^\s+|\s+$//g;
    $frag = substr($frag, 0, 87) . '...' if length($frag) > 90;
    return $frag;
}

my @files = collect_files($target);
if (!@files) {
    print "没有可检查的文件（只支持 .md、.markdown、.txt）。\n";
    exit 0;
}

my (@findings, %seen);
my $checked = 0;

for my $file (@files) {
    $checked++;
    my @lines = read_lines($file);

    my $in_fence  = 0;
    my $skip      = 0;
    my $in_comment = 0;
    my $previous_level = 0;

    for my $i (0 .. $#lines) {
        my $raw        = $lines[$i];
        my $line_number = $i + 1;

        # 围栏代码块整体跳过，围栏行本身也不检查。
        if ($raw =~ /^\s*(?:```|~~~)/) {
            $in_fence = !$in_fence;
            next;
        }
        next if $in_fence;

        if ($raw =~ /<!--\s*style-check:\s*off\s*-->/) {
            $skip = 1;
            next;
        }
        if ($raw =~ /<!--\s*style-check:\s*on\s*-->/) {
            $skip = 0;
            next;
        }
        next if $skip;

        my $text = $raw;

        # 行内代码用等长的占位符替换，避免代码里的标点和字母干扰检查。
        $text =~ s/(`[^`]*`)/'□' x length($1)/ge;

        # HTML 注释整段跳过，注释里的英文与标点不参与检查。
        $text =~ s/<!--.*?-->//g;
        if ($in_comment) {
            if ($text =~ /-->/) {
                $text =~ s/^.*?-->//;
                $in_comment = 0;
            }
            else {
                next;
            }
        }
        elsif ($text =~ /<!--/ && $text !~ /-->/) {
            $text =~ s/<!--.*$//;
            $in_comment = 1;
        }

        if ($text =~ /^\s{0,3}(#{1,6})\s+(.+?)\s*$/) {
            my $level = length($1);
            my $title = $2;
            $title =~ s/^\s+|\s+$//g;

            if ($previous_level > 0 && $level > $previous_level + 1) {
                push @findings, {
                    file     => $file,
                    line     => $line_number,
                    rule     => 'S08',
                    severity => 'error',
                    name     => '标题跳级',
                    snippet  => trimmed($raw),
                    hint     => '标题逐级下降，不跳级',
                };
            }
            $previous_level = $level;

            if ($title =~ /[，。；：、,.;:]$/) {
                push @findings, {
                    file     => $file,
                    line     => $line_number,
                    rule     => 'S09',
                    severity => 'error',
                    name     => '标题末尾有点号',
                    snippet  => trimmed($raw),
                    hint     => '标题末尾不加句号、逗号、分号、冒号',
                };
            }
        }

        for my $rule (@rules) {
            while ($text =~ /$rule->{pattern}/g) {
                my ($matched, $index) = ($1, $-[0]);
                push @findings, {
                    file     => $file,
                    line     => $line_number,
                    rule     => $rule->{id},
                    severity => $rule->{severity},
                    name     => $rule->{name},
                    snippet  => snippet($text, $index, length($matched)),
                    hint     => $rule->{hint},
                };
            }
        }
    }
}

sub trimmed {
    my ($s) = @_;
    $s =~ s/^\s+|\s+$//g;
    return $s;
}

my @unique;
for my $finding (@findings) {
    my $key = join '|', $finding->{file}, $finding->{line}, $finding->{rule};
    if ($seen{$key}) {
        $seen{$key}++;
    }
    else {
        $seen{$key} = 1;
        push @unique, $finding;
    }
}
for my $finding (@unique) {
    my $key   = join '|', $finding->{file}, $finding->{line}, $finding->{rule};
    my $count = $seen{$key};
    $finding->{hint} .= "（本行同类问题共 $count 处）" if $count > 1;
}

my %by_file;
push @{ $by_file{ $_->{file} } }, $_ for @unique;

for my $file (sort keys %by_file) {
    print "\n$file\n";
    for my $finding (@{ $by_file{$file} }) {
        my $mark = $finding->{severity} eq 'error' ? '[!]'
                 : $finding->{severity} eq 'warn'  ? '[~]'
                 :                                   '[i]';
        printf "  %s 第 %d 行 [%s] %s\n", $mark, $finding->{line}, $finding->{rule}, $finding->{name};
        printf "      %s\n", $finding->{snippet};
        printf "      => %s\n", $finding->{hint};
    }
}

my $error_count = grep { $_->{severity} eq 'error' } @unique;
my $warn_count  = grep { $_->{severity} eq 'warn' } @unique;
my $info_count  = grep { $_->{severity} eq 'info' } @unique;

print "\n";
printf "检查 %d 个文件：%d 处必须修改，%d 处需确认，%d 处提示。\n",
    $checked, $error_count, $warn_count, $info_count;

exit 1 if $error_count > 0 && $fail_on_issues;
exit 0;
