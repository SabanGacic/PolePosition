using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace PolePosition.API.Migrations
{
    /// <inheritdoc />
    public partial class LapResultUnique : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_LapResults_SessionId",
                table: "LapResults");

            migrationBuilder.CreateIndex(
                name: "IX_LapResults_SessionId_DriverId",
                table: "LapResults",
                columns: new[] { "SessionId", "DriverId" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_LapResults_SessionId_DriverId",
                table: "LapResults");

            migrationBuilder.CreateIndex(
                name: "IX_LapResults_SessionId",
                table: "LapResults",
                column: "SessionId");
        }
    }
}
