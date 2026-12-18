CREATE DATABASE QuanLySanBong
GO

USE QuanLySanBong
GO
CREATE TABLE SanBong
(
    MaSan INT IDENTITY(1,1) PRIMARY KEY,
    TenSan NVARCHAR(50) NOT NULL,
    TrangThai NVARCHAR(30) DEFAULT N'Hoạt động'
)
GO

INSERT INTO SanBong(TenSan)
VALUES
(N'Sân 01'),
(N'Sân 02'),
(N'Sân 03')
GO
CREATE TABLE DonDatSan
(
    MaDon INT IDENTITY(1,1) PRIMARY KEY,
    TenNguoiDat NVARCHAR(100),
    SoDienThoai VARCHAR(15),
    LoaiDat NVARCHAR(30),
    NgayDat DATE,
    TienSan DECIMAL(18,2),
    TienCoc DECIMAL(18,2),
    TrangThai NVARCHAR(30) DEFAULT N'Chờ cọc',
    GhiChu NVARCHAR(255)
)
GO
CREATE TABLE ChiTietLichDatSan
(
    MaChiTiet INT IDENTITY(1,1) PRIMARY KEY,
    MaDon INT,
    MaSan INT,
    NgayDa DATE,
    GioBatDau TIME,
    GioKetThuc TIME,

    FOREIGN KEY (MaDon) REFERENCES DonDatSan(MaDon),
    FOREIGN KEY (MaSan) REFERENCES SanBong(MaSan)
)
GO
CREATE TABLE BaoTriSan
(
    MaBaoTri INT IDENTITY(1,1) PRIMARY KEY,
    MaSan INT,
    NgayBaoTri DATE,
    GioBatDau TIME,
    GioKetThuc TIME,
    LyDo NVARCHAR(255),

    FOREIGN KEY (MaSan) REFERENCES SanBong(MaSan)
)
GO
CREATE TABLE NhatKyThaoTac
(
    MaNhatKy INT IDENTITY(1,1) PRIMARY KEY,
    MaDon INT,
    HanhDong NVARCHAR(100),
    LyDo NVARCHAR(255),
    NguoiThucHien NVARCHAR(100),
    ThoiGian DATETIME DEFAULT GETDATE(),

    FOREIGN KEY (MaDon) REFERENCES DonDatSan(MaDon)
)
GO
SELECT
    S.TenSan,
    C.NgayDa,
    C.GioBatDau,
    C.GioKetThuc,
    D.TenNguoiDat,
    D.TrangThai
FROM ChiTietLichDatSan C
JOIN SanBong S ON C.MaSan = S.MaSan
JOIN DonDatSan D ON C.MaDon = D.MaDon
WHERE C.NgayDa = '2026-12-18'
AND D.TrangThai <> N'Đã hủy'
ORDER BY S.MaSan, C.GioBatDau
GO
CREATE PROCEDURE TaoDonDatSan
    @TenNguoiDat NVARCHAR(100),
    @SoDienThoai VARCHAR(15),
    @MaSan INT,
    @NgayDa DATE,
    @GioBatDau TIME,
    @GioKetThuc TIME,
    @TienSan DECIMAL(18,2),
    @TienCoc DECIMAL(18,2)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @GioBatDau < '06:00'
           OR @GioKetThuc > '23:30'
           OR DATEDIFF(MINUTE, @GioBatDau, @GioKetThuc) < 60
        BEGIN
            RAISERROR(N'Thời gian đặt sân không hợp lệ!',16,1);
        END

        IF EXISTS
        (
            SELECT 1
            FROM ChiTietLichDatSan C
            JOIN DonDatSan D ON C.MaDon = D.MaDon
            WHERE C.MaSan = @MaSan
            AND C.NgayDa = @NgayDa
            AND D.TrangThai <> N'Đã hủy'
            AND C.GioBatDau < @GioKetThuc
            AND C.GioKetThuc > @GioBatDau
        )
        BEGIN
            RAISERROR(N'Sân đã có người đặt trong khung giờ này!',16,1);
        END

        IF EXISTS
        (
            SELECT 1
            FROM BaoTriSan
            WHERE MaSan = @MaSan
            AND NgayBaoTri = @NgayDa
            AND GioBatDau < @GioKetThuc
            AND GioKetThuc > @GioBatDau
        )
        BEGIN
            RAISERROR(N'Sân đang bảo trì!',16,1);
        END

        INSERT INTO DonDatSan
        (
            TenNguoiDat, SoDienThoai,
            LoaiDat, NgayDat,
            TienSan, TienCoc, TrangThai
        )
        VALUES
        (
            @TenNguoiDat, @SoDienThoai,
            N'Đặt lẻ', GETDATE(),
            @TienSan, @TienCoc, N'Chờ cọc'
        );

        DECLARE @MaDon INT = SCOPE_IDENTITY();

        INSERT INTO ChiTietLichDatSan
        VALUES
        (
            @MaDon, @MaSan, @NgayDa,
            @GioBatDau, @GioKetThuc
        );

        COMMIT TRANSACTION;

        PRINT N'Tạo đơn đặt sân thành công!';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH
END
GO
CREATE PROCEDURE DoiLichDatSan
    @MaDon INT,
    @MaSanMoi INT,
    @NgayMoi DATE,
    @GioBatDauMoi TIME,
    @GioKetThucMoi TIME,
    @LyDo NVARCHAR(255)
AS
BEGIN
    IF NOT EXISTS
    (
        SELECT 1 FROM DonDatSan
        WHERE MaDon = @MaDon
        AND TrangThai <> N'Đã hủy'
    )
    BEGIN
        RAISERROR(N'Không tìm thấy đơn đặt sân!',16,1);
        RETURN;
    END

    IF @LyDo IS NULL OR LTRIM(RTRIM(@LyDo)) = ''
    BEGIN
        RAISERROR(N'Bạn phải nhập lý do đổi lịch!',16,1);
        RETURN;
    END

    IF EXISTS
    (
        SELECT 1
        FROM ChiTietLichDatSan C
        JOIN DonDatSan D ON C.MaDon = D.MaDon
        WHERE C.MaSan = @MaSanMoi
        AND C.NgayDa = @NgayMoi
        AND D.TrangThai <> N'Đã hủy'
        AND C.GioBatDau < @GioKetThucMoi
        AND C.GioKetThuc > @GioBatDauMoi
        AND C.MaDon <> @MaDon
    )
    BEGIN
        RAISERROR(N'Khung giờ mới đã có người đặt!',16,1);
        RETURN;
    END

    UPDATE ChiTietLichDatSan
    SET MaSan = @MaSanMoi,
        NgayDa = @NgayMoi,
        GioBatDau = @GioBatDauMoi,
        GioKetThuc = @GioKetThucMoi
    WHERE MaDon = @MaDon;

    INSERT INTO NhatKyThaoTac
    (MaDon, HanhDong, LyDo, NguoiThucHien)
    VALUES
    (@MaDon, N'Đổi lịch', @LyDo, N'Nhân viên');

    PRINT N'Đổi lịch thành công!';
END
GO
CREATE PROCEDURE HuyLichDatSan
    @MaDon INT,
    @LyDo NVARCHAR(255)
AS
BEGIN
    IF @LyDo IS NULL OR LTRIM(RTRIM(@LyDo)) = ''
    BEGIN
        RAISERROR(N'Bạn phải nhập lý do hủy lịch!',16,1);
        RETURN;
    END

    UPDATE DonDatSan
    SET TrangThai = N'Đã hủy'
    WHERE MaDon = @MaDon;

    INSERT INTO NhatKyThaoTac
    (MaDon, HanhDong, LyDo, NguoiThucHien)
    VALUES
    (@MaDon, N'Hủy lịch', @LyDo, N'Nhân viên');

    PRINT N'Hủy lịch thành công!';
END
GO
INSERT INTO DonDatSan
VALUES
(N'Nguyễn Văn A','0987654321',
 N'Đặt lẻ',GETDATE(),200000,50000,
 N'Chờ cọc',N'Đặt sân buổi sáng')
GO

INSERT INTO ChiTietLichDatSan
VALUES
(1,1,'2026-12-18','08:00','09:00')
GO
SELECT * FROM SanBong

SELECT * FROM DonDatSan

SELECT * FROM ChiTietLichDatSan

SELECT * FROM BaoTriSan

SELECT * FROM NhatKyThaoTac
GO